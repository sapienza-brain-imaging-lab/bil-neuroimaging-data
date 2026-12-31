classdef (Abstract) LogicOp < ni.region.Region
	properties (GetAccess = public, SetAccess = immutable)
		operator(1,1)	string
	end

	properties (Access = public)
		region(1,:)		ni.region.Region
	end
	
	methods (Access = protected, Sealed)
		function this = LogicOp (operator, region)
			this.operator = operator;
			this.region = region;
		end

		function [weight, value] = applyRegion (this, space)
			weight = zeros(length(this.region), space.dim);
			value = weight;
			for i=1:length(this.region)
				[weight(i,:), value(i,:)] = applyRegion(this.region(i), space);
			end
			[weight, value] = applyOperator(this, weight, value);
		end

		function space = defaultSpace (this)
			if isempty(this.region)
				space = defaultSpace@ni.region.Region(this);
			else
				space = defaultSpace(this.region(1));
			end
		end
	end

	methods (Access = protected, Abstract)
		[weight, value] = applyOperator(this, weight, value)
	end
end