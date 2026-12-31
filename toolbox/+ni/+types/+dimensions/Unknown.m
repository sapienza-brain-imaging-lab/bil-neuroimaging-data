classdef Unknown < ni.types.dimensions.Dimension
	properties (Access = private)
		numElements(1,1)	double {mustBeInteger, mustBePositive} = 1
	end
	
	methods (Access = ?ni.dataset.Dataset)
		function this = Unknown (dim)
			this.type = ni.types.dimensions.DimensionType.Unknown;
			this.numElements = dim;
		end
	end
	
	methods (Access = protected)
		function dim = computeDim (this)
			dim = this.numElements;
		end
	end
end
