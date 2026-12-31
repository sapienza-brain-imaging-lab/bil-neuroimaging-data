classdef IndexList < ni.region.Region
	properties (Access = public)
		index(1,:)	double {mustBeInteger, mustBePositive}
	end

	methods (Access = public)
		function this = IndexList (index)
			if nargin
				this.index = index;
			end
		end
	end

	methods (Access = protected)
		function [weight, val] = applyRegion (this, space)
			mustBeLessThanOrEqual(this.index, space.dim);
			weight = zeros(1, space.dim);
			weight(this.index) = 1;
			val = weight;
		end
	end
end
