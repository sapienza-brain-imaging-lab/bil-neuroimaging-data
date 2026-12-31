classdef Xor < ni.region.internal.LogicOp
	methods
		function this = Xor (region)
			this = this@ni.region.internal.LogicOp("xor", region);
			checkRegions(this);
		end
	end
	
	methods (Access = protected)
		function [weight, value] = applyOperator (this, weight, value)
			checkRegions(this);
			weight = abs(weight(1,:) - weight(2,:));
			value = max(value, [], 1);
		end
	end

	methods (Access = private)
		function checkRegions (this)
			if length(this.region) ~= 2
				error('Xor needs exactly two regions, but %d were given.', length(this.region));
			end
		end
	end
end